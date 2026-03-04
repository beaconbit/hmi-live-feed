package main

import (
	"bufio"
	"bytes"
	"encoding/base64"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"
)

type imageTask struct {
	Filename  string
	Data      []byte
	Extension string
}

type ocrSpaceResponse struct {
	ParsedResults []struct {
		ParsedText        string `json:"ParsedText"`
		FileParseExitCode int    `json:"FileParseExitCode"`
		ErrorMessage      string `json:"ErrorMessage"`
		ErrorDetails      string `json:"ErrorDetails"`
	} `json:"ParsedResults"`
	OCRExitCode                  int    `json:"OCRExitCode"`
	IsErroredOnProcessing        bool   `json:"IsErroredOnProcessing"`
	ErrorMessage                 string `json:"ErrorMessage"`
	ErrorDetails                 string `json:"ErrorDetails"`
	ProcessingTimeInMilliseconds string `json:"ProcessingTimeInMilliseconds"`
}

type analysisResult struct {
	State     string `json:"state"`
	ErrorText string `json:"error_text"`
}

const (
	port               = 1234
	uploadPath         = "/frame"
	screenshotDir      = "/opt/posting/screenshots"
	counterFile        = "/var/lib/streaming/counter.txt"
	analysisLog        = "/opt/posting/analysis/response.log"
	errorLog           = "/opt/posting/analysis/error.log"
	maxUploadSize      = 1000 * 1024 * 1024 // 10 MB
	ocrAPIKeyEnv       = "OCR_SPACE_API_KEY"
	ocrEndpointEnv     = "OCR_ENDPOINT"
	defaultOCREndpoint = "https://apipro1.ocr.space/parse/image"
)

func loadEnvFile(path string) (map[string]string, error) {
	file, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer file.Close()

	env := make(map[string]string)
	scanner := bufio.NewScanner(file)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		parts := strings.SplitN(line, "=", 2)
		if len(parts) != 2 {
			continue
		}
		key := strings.TrimSpace(parts[0])
		value := strings.TrimSpace(parts[1])
		// Remove surrounding quotes if present
		if strings.HasPrefix(value, `"`) && strings.HasSuffix(value, `"`) {
			value = value[1 : len(value)-1]
		}
		env[key] = value
	}
	return env, scanner.Err()
}

var (
	counter   int
	counterMu sync.Mutex
	imageChan chan imageTask
)

func main() {
	// Parse command-line flags
	apiKeyFlag := flag.String("api-key", "", "OCR Space API key")
	endpointFlag := flag.String("endpoint", "", "OCR Space endpoint URL")
	flag.Parse()

	// Determine API key and endpoint
	apiKey := *apiKeyFlag
	endpoint := *endpointFlag

	// If not provided via flags, try to load from .env file
	if apiKey == "" || endpoint == "" {
		// Try to find .env file
		var envPath string
		if exe, err := os.Executable(); err == nil {
			exeDir := filepath.Dir(exe)
			envPath = filepath.Join(exeDir, ".env")
			if _, err := os.Stat(envPath); err != nil {
				// Fallback to current directory
				envPath = ".env"
			}
		} else {
			envPath = ".env"
		}
		if envVars, err := loadEnvFile(envPath); err == nil {
			if apiKey == "" && envVars[ocrAPIKeyEnv] != "" {
				apiKey = envVars[ocrAPIKeyEnv]
				fmt.Printf("Loaded OCR_SPACE_API_KEY from .env file (%s)\n", envPath)
			}
			if endpoint == "" && envVars[ocrEndpointEnv] != "" {
				endpoint = envVars[ocrEndpointEnv]
				fmt.Printf("Loaded OCR_ENDPOINT from .env file (%s)\n", envPath)
			}
		} else {
			fmt.Printf("Note: .env file not found or unreadable at %s: %v\n", envPath, err)
		}
	}

	// If still empty, fall back to environment variables
	if apiKey == "" {
		apiKey = os.Getenv(ocrAPIKeyEnv)
		if apiKey != "" {
			fmt.Printf("Using OCR_SPACE_API_KEY from environment variable\n")
		}
	}
	if endpoint == "" {
		endpoint = os.Getenv(ocrEndpointEnv)
		if endpoint != "" {
			fmt.Printf("Using OCR_ENDPOINT from environment variable\n")
		}
	}

	// Set environment variables for the rest of the program
	if apiKey != "" {
		os.Setenv(ocrAPIKeyEnv, apiKey)
	}
	if endpoint != "" {
		os.Setenv(ocrEndpointEnv, endpoint)
	}

	// Load counter from file
	if err := loadCounter(); err != nil {
		fmt.Printf("Failed to load counter: %v\n", err)
		counter = 0
	}

	// Ensure screenshot directory exists
	if err := os.MkdirAll(screenshotDir, 0755); err != nil {
		fmt.Printf("Failed to create screenshot directory: %v\n", err)
		os.Exit(1)
	}
	// Ensure analysis directory exists
	if err := os.MkdirAll(filepath.Dir(analysisLog), 0755); err != nil {
		fmt.Printf("Failed to create analysis directory: %v\n", err)
		os.Exit(1)
	}

	// Initialize image channel and start processing goroutine
	imageChan = make(chan imageTask, 100)
	go processImages()

	http.HandleFunc(uploadPath, uploadHandler)
	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		w.Write([]byte("Screenshot server is running. POST images to /frame\n"))
	})

	serverAddr := fmt.Sprintf(":%d", port)
	fmt.Printf("Starting screenshot server on port %d\n", port)
	fmt.Printf("Screenshots will be saved to %s\n", screenshotDir)
	if err := http.ListenAndServe(serverAddr, nil); err != nil {
		fmt.Printf("Server error: %v\n", err)
		os.Exit(1)
	}
}

func uploadHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		fmt.Printf("Rejected: method %s not allowed\n", r.Method)
		http.Error(w, "Method not allowed", http.StatusMethodNotAllowed)
		return
	}

	contentType := r.Header.Get("Content-Type")
	fmt.Printf("Request: %s %s, Content-Type: %s, Transfer-Encoding: %v, Content-Length: %d\n",
		r.Method, r.URL.Path, contentType, r.TransferEncoding, r.ContentLength)
	var data []byte
	var err error

	// Limit request size
	r.Body = http.MaxBytesReader(w, r.Body, maxUploadSize)

	if strings.HasPrefix(contentType, "multipart/") {
		// Extract boundary from Content-Type
		boundaryParts := strings.Split(contentType, "boundary=")
		if len(boundaryParts) < 2 {
			fmt.Printf("Rejected: multipart Content-Type missing boundary (%s)\n", contentType)
			http.Error(w, "multipart Content-Type missing boundary", http.StatusBadRequest)
			return
		}
		boundary := strings.Trim(boundaryParts[1], " \";")
		mr := multipart.NewReader(r.Body, boundary)
		// Read first part
		part, err := mr.NextPart()
		if err != nil {
			fmt.Printf("Rejected: failed to read multipart part: %v\n", err)
			http.Error(w, fmt.Sprintf("Failed to read multipart part: %v", err), http.StatusBadRequest)
			return
		}
		defer part.Close()
		data, err = io.ReadAll(part)
		if err != nil {
			fmt.Printf("Rejected: failed to read part data: %v\n", err)
			http.Error(w, fmt.Sprintf("Failed to read part data: %v", err), http.StatusBadRequest)
			return
		}
	} else if contentType == "image/jpg" || contentType == "image/jpeg" || contentType == "image/png" {
		// Raw image (JPEG or PNG)
		data, err = io.ReadAll(r.Body)
		if err != nil {
			fmt.Printf("Rejected: failed to read request body: %v\n", err)
			http.Error(w, fmt.Sprintf("Failed to read request body: %v", err), http.StatusBadRequest)
			return
		}
	} else {
		fmt.Printf("Rejected: unsupported Content-Type: %s\n", contentType)
		http.Error(w, "Content-Type must be image/jpg, image/jpeg, image/png, or multipart", http.StatusUnsupportedMediaType)
		return
	}

	// Generate filename with correct extension
	counterMu.Lock()
	counter++
	var extension string
	if contentType == "image/png" {
		extension = "png"
	} else {
		extension = "jpg"
	}
	filename := fmt.Sprintf("%03d.%s", counter, extension)
	if err := saveCounter(); err != nil {
		counterMu.Unlock()
		fmt.Printf("Failed to save counter: %v\n", err)
		http.Error(w, "Internal server error", http.StatusInternalServerError)
		return
	}
	counterMu.Unlock()

	// Write file
	filePath := filepath.Join(screenshotDir, filename)
	if err := os.WriteFile(filePath, data, 0644); err != nil {
		fmt.Printf("Failed to write file %s: %v\n", filePath, err)
		http.Error(w, "Failed to save screenshot", http.StatusInternalServerError)
		return
	}

	// Log success
	timestamp := time.Now().Format("2006-01-02 15:04:05")
	fmt.Printf("%s Saved screenshot: %s (%d bytes)\n", timestamp, filename, len(data))

	// Send to image analysis channel (non-blocking)
	task := imageTask{Filename: filename, Data: data, Extension: extension}
	select {
	case imageChan <- task:
		// sent
	default:
		fmt.Printf("Image analysis channel full, skipping analysis for %s\n", filename)
	}

	w.WriteHeader(http.StatusOK)
	w.Write([]byte(fmt.Sprintf("Screenshot saved as %s\n", filename)))
}

func loadCounter() error {
	data, err := os.ReadFile(counterFile)
	if err != nil {
		if os.IsNotExist(err) {
			counter = 0
			return nil
		}
		return err
	}
	val, err := strconv.Atoi(string(data))
	if err != nil {
		return err
	}
	counter = val
	return nil
}

func saveCounter() error {
	// Ensure directory exists
	dir := filepath.Dir(counterFile)
	if err := os.MkdirAll(dir, 0755); err != nil {
		return err
	}
	data := []byte(strconv.Itoa(counter))
	return os.WriteFile(counterFile, data, 0644)
}

func processImages() {
	apiKey := os.Getenv(ocrAPIKeyEnv)
	hasKey := apiKey != ""
	if !hasKey {
		fmt.Printf("%s environment variable not set, image analysis will be skipped\n", ocrAPIKeyEnv)
	} else {
		fmt.Printf("API key loaded from environment variable %s (length: %d)\n", ocrAPIKeyEnv, len(apiKey))
	}
	for task := range imageChan {
		go func(t imageTask) {
			defer func() {
				if r := recover(); r != nil {
					fmt.Printf("Panic in analysis goroutine for %s: %v\n", t.Filename, r)
				}
			}()
			if !hasKey {
				fmt.Printf("Skipping analysis for %s (no API key)\n", t.Filename)
				return
			}
			// Encode as base64
			base64Str := base64.StdEncoding.EncodeToString(t.Data)
			rawJSON, analysisJSON, err := callOCRSpace(apiKey, base64Str, t.Extension)
			if err != nil {
				fmt.Printf("Error calling OCR.space for %s: %v\n", t.Filename, err)
				return
			}
			// Write raw OCR response to analysis.log
			timestamp := time.Now().Format("2006-01-02 15:04:05")
			analysisLine := fmt.Sprintf("%s %s %s\n", timestamp, t.Filename, rawJSON)
			if err := writeToFile(analysisLog, analysisLine); err != nil {
				fmt.Printf("Error writing to analysis.log for %s: %v\n", t.Filename, err)
			}
			// Parse analysis JSON to extract error text
			var analysis analysisResult
			if err := json.Unmarshal([]byte(analysisJSON), &analysis); err != nil {
				fmt.Printf("Failed to parse analysis JSON for %s: %v\n", t.Filename, err)
				return
			}
			fmt.Printf("Analysis for %s: state=%s error_text=%q\n", t.Filename, analysis.State, analysis.ErrorText)
			// If error text exists, write to error.log
			if analysis.ErrorText != "" {
				errorLine := fmt.Sprintf("%s %s %q\n", timestamp, t.Filename, analysis.ErrorText)
				if err := writeToFile(errorLog, errorLine); err != nil {
					fmt.Printf("Error writing to error.log for %s: %v\n", t.Filename, err)
				}
			}
		}(task)
	}
}

func callOCRSpace(apiKey, imageBase64, extension string) (rawJSON string, analysisJSON string, err error) {
	// Map extension to MIME type
	mime := "jpeg"
	if extension == "png" {
		mime = "png"
	}
	// Construct data URI
	dataURI := "data:image/" + mime + ";base64," + imageBase64

	// Create form data
	formData := map[string]string{
		"base64Image":       dataURI,
		"language":          "eng",
		"isOverlayRequired": "false",
		"OCREngine":         "2",
		"scale":             "true",
	}

	// Encode as form data
	var buf bytes.Buffer
	writer := multipart.NewWriter(&buf)
	for key, val := range formData {
		writer.WriteField(key, val)
	}
	writer.Close()

	// Get OCR endpoint from environment or use default
	endpoint := os.Getenv(ocrEndpointEnv)
	if endpoint == "" {
		endpoint = defaultOCREndpoint
	}

	client := &http.Client{Timeout: 30 * time.Second}
	req, err := http.NewRequest("POST", endpoint, &buf)
	if err != nil {
		return "", "", fmt.Errorf("failed to create request: %w", err)
	}
	req.Header.Set("apikey", apiKey)
	req.Header.Set("Content-Type", writer.FormDataContentType())
	resp, err := client.Do(req)
	if err != nil {
		return "", "", fmt.Errorf("failed to send request: %w", err)
	}
	defer resp.Body.Close()
	bodyBytes, err := io.ReadAll(resp.Body)
	if err != nil {
		return "", "", fmt.Errorf("failed to read response body: %w", err)
	}
	if resp.StatusCode != http.StatusOK {
		return "", "", fmt.Errorf("OCR API request failed with status %d: %s", resp.StatusCode, string(bodyBytes))
	}
	var ocrResp ocrSpaceResponse
	if err := json.Unmarshal(bodyBytes, &ocrResp); err != nil {
		return "", "", fmt.Errorf("failed to decode OCR response: %w", err)
	}
	if ocrResp.IsErroredOnProcessing {
		return "", "", fmt.Errorf("OCR processing error: %s (details: %s)", ocrResp.ErrorMessage, ocrResp.ErrorDetails)
	}
	if len(ocrResp.ParsedResults) == 0 {
		return "", "", fmt.Errorf("no parsed results in OCR response")
	}
	extractedText := ocrResp.ParsedResults[0].ParsedText

	// Analyze text to determine state and error text
	analysis := analyzeText(extractedText)

	// Marshal analysis to JSON
	jsonData, err := json.Marshal(analysis)
	if err != nil {
		return "", "", fmt.Errorf("failed to marshal analysis result: %w", err)
	}
	return string(bodyBytes), string(jsonData), nil
}

func analyzeText(text string) analysisResult {
	// Normalize text: lowercase, trim whitespace
	lowerText := strings.ToLower(strings.TrimSpace(text))

	// Define keyword sets
	errorKeywords := []string{"error", "failed", "exception", "crash", "fatal", "unable", "cannot", "invalid"}
	warningKeywords := []string{"warning", "caution", "notice", "alert", "attention"}

	// Check for error keywords
	for _, kw := range errorKeywords {
		if strings.Contains(lowerText, kw) {
			// Extract error context (first line containing keyword)
			lines := strings.Split(text, "\n")
			for _, line := range lines {
				if strings.Contains(strings.ToLower(line), kw) {
					return analysisResult{
						State:     "error state",
						ErrorText: strings.TrimSpace(line),
					}
				}
			}
		}
	}

	// Check for warning keywords
	for _, kw := range warningKeywords {
		if strings.Contains(lowerText, kw) {
			lines := strings.Split(text, "\n")
			for _, line := range lines {
				if strings.Contains(strings.ToLower(line), kw) {
					return analysisResult{
						State:     "warning state",
						ErrorText: strings.TrimSpace(line),
					}
				}
			}
		}
	}

	// If no error/warning keywords found, assume normal state
	return analysisResult{
		State:     "normal state",
		ErrorText: "",
	}
}

func writeToFile(filepath, content string) error {
	f, err := os.OpenFile(filepath, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0644)
	if err != nil {
		return err
	}
	defer f.Close()
	if _, err := f.WriteString(content); err != nil {
		return err
	}
	return nil
}

func writeResult(filename, result string) error {
	var analysis analysisResult
	if err := json.Unmarshal([]byte(result), &analysis); err != nil {
		return fmt.Errorf("failed to parse model output as JSON: %w", err)
	}
	// Create a line with timestamp, filename, state, error text
	timestamp := time.Now().Format("2006-01-02 15:04:05")
	line := fmt.Sprintf("%s %s state=%s error_text=%q\n", timestamp, filename, analysis.State, analysis.ErrorText)
	// Append to analysis log
	f, err := os.OpenFile(analysisLog, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0644)
	if err != nil {
		return err
	}
	defer f.Close()
	if _, err := f.WriteString(line); err != nil {
		return err
	}
	return nil
}
