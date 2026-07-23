# scraper.py -- Base class (top of file)

import requests
import time
import random
import logging
import sqlite3
import json
import subprocess
import hashlib
from datetime import datetime, timedelta
from abc import ABC, abstractmethod
from typing import List, Dict, Optional
from bs4 import BeautifulSoup
import feedparser

from schema import SCHEMA, init_db  # database schema lives in schema.py

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
DB_PATH = "/opt/job-scraper/data/jobs.db"
LOG_PATH = "/opt/job-scraper/logs/scraper.log"
UA_FILE = "/opt/job-scraper/user-agents.txt"

# Loaded from config.py or environment variables
ANTHROPIC_API_KEY = "YOUR_ANTHROPIC_API_KEY"       # placeholder
RESEND_API_KEY = "YOUR_RESEND_API_KEY"             # placeholder
EMAIL_FROM = "jobs@yourdomain.com"                 # placeholder
EMAIL_TO = "you@example.com"                       # placeholder

# Proxy for LinkedIn (residential/mobile IP required)
PROXY_HOST = "proxy.example.com"                   # placeholder
PROXY_PORT = "10000"                               # placeholder
PROXY_USER = "your_proxy_user"                     # placeholder
PROXY_PASS = "your_proxy_pass"                     # placeholder

TARGET_SKILLS = [
    "Python", "DevOps", "VoIP", "Asterisk", "SIP",
    "Linux", "Docker", "Kubernetes", "Terraform",
    "PostgreSQL", "MySQL", "FastAPI", "Django",
    "AWS", "GCP", "CI/CD", "Ansible", "Prometheus",
    "Grafana", "Networking", "SRE", "Platform Engineering"
]

logging.basicConfig(
    filename=LOG_PATH,
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S"
)
log = logging.getLogger("scraper")


def load_user_agents() -> List[str]:
    """Load user-agent strings from file, one per line."""
    try:
        with open(UA_FILE) as f:
            agents = [line.strip() for line in f if line.strip() and not line.startswith("#")]
        return agents if agents else [
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
            "(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
        ]
    except FileNotFoundError:
        return [
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
            "(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
        ]


USER_AGENTS = load_user_agents()


class JobListing:
    """Normalized job listing from any source."""

    def __init__(self, source: str, external_id: str, title: str, url: str,
                 company: str = None, location: str = None,
                 description: str = None, tags: str = None,
                 salary_min: int = None, salary_max: int = None,
                 salary_currency: str = "USD", posted_date: str = None):
        self.source = source
        self.external_id = external_id
        self.title = title
        self.url = url
        self.company = company
        self.location = location
        self.description = description
        self.tags = tags
        self.salary_min = salary_min
        self.salary_max = salary_max
        self.salary_currency = salary_currency
        self.posted_date = posted_date


class BaseScraper(ABC):
    """Base class for all job board scrapers."""

    def __init__(self, name: str, base_url: str, use_proxy: bool = False):
        self.name = name
        self.base_url = base_url
        self.use_proxy = use_proxy
        self.session = requests.Session()
        self.session.headers.update({
            "User-Agent": random.choice(USER_AGENTS),
            "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
            "Accept-Language": "en-US,en;q=0.9",
            "Accept-Encoding": "gzip, deflate, br",
            "Connection": "keep-alive",
        })
        if use_proxy:
            proxy_url = f"http://{PROXY_USER}:{PROXY_PASS}@{PROXY_HOST}:{PROXY_PORT}"
            self.session.proxies = {"http": proxy_url, "https": proxy_url}

    def get(self, url: str, max_retries: int = 3, delay_range: tuple = (2, 5),
            **kwargs) -> Optional[requests.Response]:
        """HTTP GET with retry logic and random delays."""
        for attempt in range(1, max_retries + 1):
            try:
                # Rotate user agent on each retry
                self.session.headers["User-Agent"] = random.choice(USER_AGENTS)

                resp = self.session.get(url, timeout=30, **kwargs)

                if resp.status_code == 429:
                    wait = int(resp.headers.get("Retry-After", 60))
                    log.warning(f"[{self.name}] Rate limited. Waiting {wait}s")
                    time.sleep(wait)
                    continue

                if resp.status_code == 403:
                    log.warning(f"[{self.name}] 403 Forbidden on attempt {attempt}")
                    time.sleep(random.uniform(10, 30))
                    continue

                resp.raise_for_status()
                return resp

            except requests.RequestException as e:
                log.warning(f"[{self.name}] Attempt {attempt}/{max_retries} failed: {e}")
                if attempt < max_retries:
                    time.sleep(random.uniform(*delay_range))

        log.error(f"[{self.name}] All {max_retries} attempts failed for {url}")
        return None

    @abstractmethod
    def scrape(self) -> List[JobListing]:
        """Scrape job listings. Implemented by each source."""
        pass

    def save_jobs(self, jobs: List[JobListing]) -> Dict[str, int]:
        """Save jobs to SQLite. Returns counts of new vs duplicate."""
        conn = sqlite3.connect(DB_PATH)
        cursor = conn.cursor()
        new_count = 0
        dup_count = 0

        for job in jobs:
            try:
                cursor.execute("""
                    INSERT OR IGNORE INTO jobs
                    (source, external_id, title, company, location, url,
                     description, tags, salary_min, salary_max,
                     salary_currency, posted_date)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, (
                    job.source, job.external_id, job.title, job.company,
                    job.location, job.url, job.description, job.tags,
                    job.salary_min, job.salary_max, job.salary_currency,
                    job.posted_date
                ))
                if cursor.rowcount > 0:
                    new_count += 1
                else:
                    dup_count += 1
            except sqlite3.Error as e:
                log.error(f"[{self.name}] DB error saving job {job.external_id}: {e}")

        conn.commit()
        conn.close()
        return {"new": new_count, "duplicate": dup_count}

class RemoteOKScraper(BaseScraper):
    """Scrapes RemoteOK's public JSON API."""

    def __init__(self):
        super().__init__("remoteok", "https://remoteok.com")

    def scrape(self) -> List[JobListing]:
        log.info(f"[{self.name}] Starting scrape")
        resp = self.get(f"{self.base_url}/api")
        if not resp:
            return []

        data = resp.json()
        jobs = []

        # First element is a metadata object, skip it
        for item in data[1:]:
            try:
                # Build external ID from their slug or id
                ext_id = str(item.get("id", ""))
                if not ext_id:
                    continue

                # Parse salary if available
                salary_min = None
                salary_max = None
                if item.get("salary_min"):
                    try:
                        salary_min = int(item["salary_min"])
                    except (ValueError, TypeError):
                        pass
                if item.get("salary_max"):
                    try:
                        salary_max = int(item["salary_max"])
                    except (ValueError, TypeError):
                        pass

                # Tags come as a list
                tags_list = item.get("tags", [])
                tags_str = ", ".join(tags_list) if tags_list else None

                jobs.append(JobListing(
                    source=self.name,
                    external_id=ext_id,
                    title=item.get("position", "Unknown"),
                    company=item.get("company", None),
                    location=item.get("location", "Remote"),
                    url=f"{self.base_url}/remote-jobs/{item.get('slug', ext_id)}",
                    description=item.get("description", ""),
                    tags=tags_str,
                    salary_min=salary_min,
                    salary_max=salary_max,
                    posted_date=item.get("date", "")[:10],  # YYYY-MM-DD
                ))
            except Exception as e:
                log.warning(f"[{self.name}] Failed to parse job: {e}")

        log.info(f"[{self.name}] Found {len(jobs)} jobs")
        return jobs


class WWRScraper(BaseScraper):
    """Scrapes We Work Remotely category pages (HTML parsing)."""

    CATEGORIES = [
        "remote-jobs/programming",
        "remote-jobs/devops-sysadmin",
        "remote-jobs/infosec",
    ]

    def __init__(self):
        super().__init__("wwr", "https://weworkremotely.com")

    def scrape(self) -> List[JobListing]:
        log.info(f"[{self.name}] Starting scrape")
        jobs = []

        for category in self.CATEGORIES:
            time.sleep(random.uniform(2, 4))  # Polite delay between pages
            resp = self.get(f"{self.base_url}/categories/{category}")
            if not resp:
                continue

            soup = BeautifulSoup(resp.text, "lxml")
            listings = soup.select("li.feature, li:not(.ad)")

            for li in listings:
                try:
                    link = li.select_one("a[href*='/remote-jobs/']")
                    if not link:
                        continue

                    href = link.get("href", "")
                    if not href or "/remote-jobs/" not in href:
                        continue

                    # External ID from URL path
                    ext_id = hashlib.md5(href.encode()).hexdigest()[:16]

                    # Extract text fields
                    title_el = li.select_one(".title")
                    company_el = li.select_one(".company")
                    region_el = li.select_one(".region")

                    title = title_el.get_text(strip=True) if title_el else link.get_text(strip=True)
                    company = company_el.get_text(strip=True) if company_el else None
                    location = region_el.get_text(strip=True) if region_el else "Remote"

                    full_url = f"{self.base_url}{href}" if href.startswith("/") else href

                    jobs.append(JobListing(
                        source=self.name,
                        external_id=ext_id,
                        title=title,
                        company=company,
                        location=location,
                        url=full_url,
                        tags=category.split("/")[-1],
                    ))
                except Exception as e:
                    log.warning(f"[{self.name}] Parse error in {category}: {e}")

        log.info(f"[{self.name}] Found {len(jobs)} jobs")
        return jobs

    def enrich_job(self, job: JobListing) -> JobListing:
        """Fetch individual job page to get full description.
        Call this selectively -- adds one HTTP request per job."""
        resp = self.get(job.url)
        if resp:
            soup = BeautifulSoup(resp.text, "lxml")
            content = soup.select_one(".listing-container")
            if content:
                job.description = content.get_text(separator="\n", strip=True)
        return job


class LinkedInScraper(BaseScraper):
    """Scrapes LinkedIn job search (guest API, no auth required)."""

    SEARCH_QUERIES = [
        "DevOps engineer remote",
        "Python developer remote",
        "VoIP engineer remote",
        "SRE site reliability remote",
        "Platform engineer remote",
    ]

    def __init__(self):
        super().__init__("linkedin", "https://www.linkedin.com", use_proxy=True)
        # LinkedIn-specific headers to mimic a real browser
        self.session.headers.update({
            "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,"
                      "image/avif,image/webp,image/apng,*/*;q=0.8",
            "Sec-Ch-Ua": '"Chromium";v="124", "Google Chrome";v="124"',
            "Sec-Ch-Ua-Mobile": "?0",
            "Sec-Ch-Ua-Platform": '"Windows"',
            "Sec-Fetch-Dest": "document",
            "Sec-Fetch-Mode": "navigate",
            "Sec-Fetch-Site": "none",
            "Sec-Fetch-User": "?1",
            "Upgrade-Insecure-Requests": "1",
        })

    def scrape(self) -> List[JobListing]:
        log.info(f"[{self.name}] Starting scrape via proxy")
        jobs = []

        for query in self.SEARCH_QUERIES:
            time.sleep(random.uniform(8, 15))  # Longer delays for LinkedIn

            # LinkedIn guest job search URL
            search_url = (
                f"{self.base_url}/jobs/search/"
                f"?keywords={requests.utils.quote(query)}"
                f"&location=Worldwide"
                f"&f_WT=2"           # Remote filter
                f"&f_TPR=r86400"     # Posted in last 24 hours
                f"&position=1&pageNum=0"
            )

            resp = self.get(search_url, max_retries=2, delay_range=(10, 20))
            if not resp:
                log.warning(f"[{self.name}] Failed to fetch results for: {query}")
                continue

            soup = BeautifulSoup(resp.text, "lxml")

            # LinkedIn renders job cards in various container classes
            # This targets the guest/public job search page structure
            cards = soup.select(
                "div.base-card, "
                "div.base-search-card, "
                "li.result-card"
            )

            for card in cards:
                try:
                    title_el = card.select_one(
                        "h3.base-search-card__title, "
                        "span.sr-only, "
                        "h3"
                    )
                    company_el = card.select_one(
                        "h4.base-search-card__subtitle, "
                        "a.hidden-nested-link"
                    )
                    location_el = card.select_one(
                        "span.job-search-card__location"
                    )
                    link_el = card.select_one("a.base-card__full-link, a[href*='/jobs/view/']")
                    time_el = card.select_one("time")

                    if not title_el or not link_el:
                        continue

                    href = link_el.get("href", "")
                    # Extract LinkedIn job ID from URL
                    # URLs look like: /jobs/view/123456789/
                    ext_id = ""
                    for segment in href.split("/"):
                        if segment.isdigit() and len(segment) > 5:
                            ext_id = segment
                            break
                    if not ext_id:
                        ext_id = hashlib.md5(href.encode()).hexdigest()[:16]

                    title = title_el.get_text(strip=True)
                    company = company_el.get_text(strip=True) if company_el else None
                    location = location_el.get_text(strip=True) if location_el else "Remote"
                    posted = time_el.get("datetime", "")[:10] if time_el else None

                    # Clean the URL (remove tracking params)
                    clean_url = href.split("?")[0] if "?" in href else href
                    if clean_url.startswith("/"):
                        clean_url = f"{self.base_url}{clean_url}"

                    jobs.append(JobListing(
                        source=self.name,
                        external_id=ext_id,
                        title=title,
                        company=company,
                        location=location,
                        url=clean_url,
                        posted_date=posted,
                        tags=query,  # Store the search query as context
                    ))
                except Exception as e:
                    log.warning(f"[{self.name}] Parse error: {e}")

        # Deduplicate within this scrape (same job appears in multiple queries)
        seen = set()
        unique_jobs = []
        for job in jobs:
            if job.external_id not in seen:
                seen.add(job.external_id)
                unique_jobs.append(job)

        log.info(f"[{self.name}] Found {len(unique_jobs)} unique jobs "
                 f"({len(jobs) - len(unique_jobs)} cross-query duplicates)")
        return unique_jobs


class JobicyScraper(BaseScraper):
    """Scrapes Jobicy's RSS feed."""

    FEEDS = [
        "https://jobicy.com/feed/newjobs?tag=devops",
        "https://jobicy.com/feed/newjobs?tag=python",
        "https://jobicy.com/feed/newjobs?tag=sre",
        "https://jobicy.com/feed/newjobs?tag=linux",
    ]

    def __init__(self):
        super().__init__("jobicy", "https://jobicy.com")

    def scrape(self) -> List[JobListing]:
        log.info(f"[{self.name}] Starting RSS scrape")
        jobs = []

        for feed_url in self.FEEDS:
            time.sleep(random.uniform(1, 2))
            resp = self.get(feed_url)
            if not resp:
                continue

            feed = feedparser.parse(resp.text)

            for entry in feed.entries:
                try:
                    # Jobicy RSS entries have: title, link, published, summary
                    ext_id = hashlib.md5(entry.link.encode()).hexdigest()[:16]

                    # Parse the title -- often "Job Title at Company"
                    title = entry.title
                    company = None
                    if " at " in title:
                        parts = title.rsplit(" at ", 1)
                        title = parts[0].strip()
                        company = parts[1].strip()

                    # Extract published date
                    posted = None
                    if hasattr(entry, "published_parsed") and entry.published_parsed:
                        posted = time.strftime("%Y-%m-%d", entry.published_parsed)

                    # Summary contains HTML description
                    description = ""
                    if hasattr(entry, "summary"):
                        desc_soup = BeautifulSoup(entry.summary, "lxml")
                        description = desc_soup.get_text(separator="\n", strip=True)

                    jobs.append(JobListing(
                        source=self.name,
                        external_id=ext_id,
                        title=title,
                        company=company,
                        url=entry.link,
                        description=description,
                        posted_date=posted,
                    ))
                except Exception as e:
                    log.warning(f"[{self.name}] RSS parse error: {e}")

        # Deduplicate across feeds
        seen = set()
        unique = []
        for job in jobs:
            if job.external_id not in seen:
                seen.add(job.external_id)
                unique.append(job)

        log.info(f"[{self.name}] Found {len(unique)} unique jobs from RSS")
        return unique


class HimalayasScraper(BaseScraper):
    """Scrapes Himalayas public job API."""

    def __init__(self):
        super().__init__("himalayas", "https://himalayas.app")

    def scrape(self) -> List[JobListing]:
        log.info(f"[{self.name}] Starting API scrape")
        jobs = []

        # Himalayas API endpoint for job listings
        api_url = f"{self.base_url}/jobs/api"
        params = {
            "limit": 50,
            "offset": 0,
        }

        resp = self.get(api_url, params=params)
        if not resp:
            return []

        try:
            data = resp.json()
        except (json.JSONDecodeError, ValueError):
            log.error(f"[{self.name}] Invalid JSON response")
            return []

        job_list = data.get("jobs", data) if isinstance(data, dict) else data
        if not isinstance(job_list, list):
            log.error(f"[{self.name}] Unexpected response structure")
            return []

        for item in job_list:
            try:
                ext_id = str(item.get("id", item.get("slug", "")))
                if not ext_id:
                    continue

                # Parse salary range if available
                salary_min = None
                salary_max = None
                comp = item.get("compensation", {}) or {}
                if comp:
                    salary_min = comp.get("min")
                    salary_max = comp.get("max")

                # Categories/tags
                categories = item.get("categories", [])
                tags = ", ".join(categories) if categories else None

                jobs.append(JobListing(
                    source=self.name,
                    external_id=ext_id,
                    title=item.get("title", "Unknown"),
                    company=item.get("companyName", item.get("company_name")),
                    location=item.get("location", "Remote"),
                    url=item.get("applicationLink",
                         item.get("url",
                         f"{self.base_url}/jobs/{item.get('slug', ext_id)}")),
                    description=item.get("description", ""),
                    tags=tags,
                    salary_min=salary_min,
                    salary_max=salary_max,
                    posted_date=item.get("pubDate", item.get("published_at", ""))[:10],
                ))
            except Exception as e:
                log.warning(f"[{self.name}] Parse error: {e}")

        log.info(f"[{self.name}] Found {len(jobs)} jobs")
        return jobs


def score_jobs_with_ai(jobs: List[dict]) -> List[dict]:
    """Score a batch of jobs using Claude AI via the Anthropic API.

    Args:
        jobs: List of dicts with at minimum 'id', 'title', 'company',
              'description', 'tags', 'url' keys.

    Returns:
        The same list with 'ai_score' and 'ai_reasoning' populated.
    """
    if not jobs:
        return jobs

    log.info(f"Scoring {len(jobs)} jobs with Claude AI")

    # Build the skills context
    skills_str = ", ".join(TARGET_SKILLS)

    for job in jobs:
        try:
            # Truncate description to avoid token waste
            desc = (job.get("description") or "")[:3000]
            tags = job.get("tags") or "none"
            title = job.get("title", "Unknown")
            company = job.get("company") or "Unknown"

            prompt = f"""You are a job relevance scoring engine. Score this job listing
on a scale of 0 to 10 based on how well it matches the candidate's target skills
and preferences.

TARGET SKILLS (in order of priority):
{skills_str}

CANDIDATE PREFERENCES:
- Strongly prefers remote positions
- Values DevOps/infrastructure/platform roles
- Interested in VoIP/telecom if combined with modern tooling
- Prefers companies with 50-500 employees (startups to mid-size)
- Avoids: pure frontend, mobile app development, blockchain/web3, unpaid internships

JOB LISTING:
Title: {title}
Company: {company}
Tags: {tags}
Description:
{desc}

SCORING RUBRIC:
- 9-10: Perfect match. Multiple target skills required. Remote. Good company signals.
- 7-8: Strong match. At least 2-3 target skills. Mostly remote.
- 5-6: Moderate match. Some skill overlap but not core focus.
- 3-4: Weak match. Tangentially related or missing key preferences.
- 1-2: Poor match. Different domain entirely.
- 0: Completely irrelevant (wrong field, spam, expired).

Respond with ONLY a JSON object, no other text:
{{"score": <number 0-10>, "reasoning": "<1-2 sentence explanation>"}}"""

            # Call Claude API via curl (works without SDK installed)
            result = subprocess.run(
                [
                    "curl", "-s",
                    "https://api.anthropic.com/v1/messages",
                    "-H", f"x-api-key: {ANTHROPIC_API_KEY}",
                    "-H", "anthropic-version: 2023-06-01",
                    "-H", "content-type: application/json",
                    "-d", json.dumps({
                        "model": "claude-haiku-4-20250414",
                        "max_tokens": 150,
                        "messages": [
                            {"role": "user", "content": prompt}
                        ]
                    })
                ],
                capture_output=True, text=True, timeout=30
            )

            if result.returncode != 0:
                log.warning(f"AI scoring failed for job {job['id']}: {result.stderr}")
                continue

            response = json.loads(result.stdout)
            content = response.get("content", [{}])[0].get("text", "")

            # Parse the JSON response
            # Handle cases where Claude wraps it in markdown code blocks
            content = content.strip()
            if content.startswith("```"):
                content = content.split("\n", 1)[1].rsplit("```", 1)[0].strip()

            score_data = json.loads(content)
            job["ai_score"] = float(score_data.get("score", 0))
            job["ai_reasoning"] = score_data.get("reasoning", "")

            log.info(f"  Job {job['id']}: {title[:50]} -> Score: {job['ai_score']}")

            # Small delay between API calls to stay within rate limits
            time.sleep(0.5)

        except (json.JSONDecodeError, KeyError, subprocess.TimeoutExpired) as e:
            log.warning(f"AI scoring error for job {job['id']}: {e}")
            job["ai_score"] = None
            job["ai_reasoning"] = f"Scoring failed: {e}"

    return jobs


def save_scores(jobs: List[dict]):
    """Persist AI scores back to the database."""
    conn = sqlite3.connect(DB_PATH)
    cursor = conn.cursor()
    now = datetime.now().isoformat()

    for job in jobs:
        if job.get("ai_score") is not None:
            cursor.execute("""
                UPDATE jobs
                SET ai_score = ?, ai_reasoning = ?, scored_at = ?
                WHERE id = ?
            """, (job["ai_score"], job.get("ai_reasoning", ""), now, job["id"]))

    conn.commit()
    conn.close()
    log.info(f"Saved scores for {len(jobs)} jobs")


def generate_email_html(jobs: List[dict], stats: dict) -> str:
    """Generate the HTML email digest.

    Args:
        jobs: Scored jobs sorted by ai_score descending.
        stats: Dict with 'total_scraped', 'new_jobs', 'sources' counts.

    Returns:
        Complete HTML string ready for email sending.
    """

    today = datetime.now().strftime("%A, %B %d, %Y")

    def score_color(score: float) -> str:
        """Return a hex colour based on score."""
        if score >= 8:
            return "#22c55e"   # green
        elif score >= 6:
            return "#3b82f6"   # blue
        elif score >= 4:
            return "#f59e0b"   # amber
        else:
            return "#94a3b8"   # gray

    def score_label(score: float) -> str:
        if score >= 8:
            return "Excellent Match"
        elif score >= 6:
            return "Good Match"
        elif score >= 4:
            return "Possible Match"
        else:
            return "Low Match"

    # Build job rows
    job_rows = ""
    for i, job in enumerate(jobs):
        score = job.get("ai_score", 0) or 0
        color = score_color(score)
        label = score_label(score)

        salary = ""
        if job.get("salary_min") or job.get("salary_max"):
            s_min = f"${job['salary_min']:,}" if job.get("salary_min") else "?"
            s_max = f"${job['salary_max']:,}" if job.get("salary_max") else "?"
            currency = job.get("salary_currency", "USD")
            salary = f"{s_min} - {s_max} {currency}"

        company = job.get("company") or "Unknown Company"
        source = job.get("source", "").replace("_", " ").title()
        reasoning = job.get("ai_reasoning") or ""
        location = job.get("location") or "Remote"
        tags = job.get("tags") or ""

        job_rows += f"""
        <tr style="border-bottom: 1px solid #e2e8f0;">
            <td style="padding: 16px 12px; vertical-align: top; width: 60px; text-align: center;">
                <div style="background-color: {color}; color: white; font-size: 18px;
                            font-weight: bold; border-radius: 8px; padding: 8px 4px;
                            line-height: 1.2;">
                    {score:.0f}
                </div>
                <div style="font-size: 10px; color: #64748b; margin-top: 4px;">
                    {label}
                </div>
            </td>
            <td style="padding: 16px 12px; vertical-align: top;">
                <a href="{job['url']}"
                   style="color: #1e293b; text-decoration: none; font-size: 16px;
                          font-weight: 600; line-height: 1.4;">
                    {job['title']}
                </a>
                <div style="margin-top: 4px; color: #475569; font-size: 14px;">
                    {company}
                    <span style="color: #94a3b8; margin: 0 6px;">|</span>
                    {location}
                    {f'<span style="color: #94a3b8; margin: 0 6px;">|</span>{salary}' if salary else ''}
                </div>
                <div style="margin-top: 6px; color: #64748b; font-size: 13px;
                            font-style: italic;">
                    {reasoning}
                </div>
                <div style="margin-top: 6px;">
                    <span style="display: inline-block; background: #f1f5f9; color: #475569;
                                 font-size: 11px; padding: 2px 8px; border-radius: 4px;
                                 margin-right: 4px;">
                        {source}
                    </span>
                    {''.join(f'<span style="display: inline-block; background: #f1f5f9; color: #475569; font-size: 11px; padding: 2px 8px; border-radius: 4px; margin-right: 4px;">{t.strip()}</span>' for t in tags.split(",")[:4] if t.strip()) if tags else ''}
                </div>
            </td>
        </tr>"""

    # Source breakdown
    source_rows = ""
    for source, counts in stats.get("sources", {}).items():
        source_rows += f"""
            <tr>
                <td style="padding: 4px 8px; font-size: 13px; color: #475569;">
                    {source.replace('_', ' ').title()}
                </td>
                <td style="padding: 4px 8px; font-size: 13px; color: #1e293b;
                           text-align: right; font-weight: 600;">
                    {counts.get('new', 0)} new
                </td>
                <td style="padding: 4px 8px; font-size: 13px; color: #94a3b8;
                           text-align: right;">
                    {counts.get('duplicate', 0)} seen
                </td>
            </tr>"""

    html = f"""<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Job Digest - {today}</title>
</head>
<body style="margin: 0; padding: 0; background-color: #f8fafc;
             font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto,
             'Helvetica Neue', Arial, sans-serif;">

    <!-- Header -->
    <table width="100%" cellpadding="0" cellspacing="0"
           style="background: linear-gradient(135deg, #1e293b 0%, #334155 100%);">
        <tr>
            <td style="padding: 32px 24px; text-align: center;">
                <h1 style="color: white; margin: 0; font-size: 24px; font-weight: 700;">
                    Job Digest
                </h1>
                <p style="color: #94a3b8; margin: 8px 0 0; font-size: 14px;">
                    {today}
                </p>
            </td>
        </tr>
    </table>

    <!-- Summary Stats -->
    <table width="100%" cellpadding="0" cellspacing="0"
           style="max-width: 640px; margin: 0 auto;">
        <tr>
            <td style="padding: 24px;">
                <table width="100%" cellpadding="0" cellspacing="0"
                       style="background: white; border-radius: 12px;
                              box-shadow: 0 1px 3px rgba(0,0,0,0.1);">
                    <tr>
                        <td style="padding: 20px; text-align: center;
                                   border-right: 1px solid #e2e8f0;">
                            <div style="font-size: 28px; font-weight: 700;
                                        color: #1e293b;">
                                {stats.get('new_jobs', 0)}
                            </div>
                            <div style="font-size: 12px; color: #64748b;
                                        text-transform: uppercase; letter-spacing: 0.05em;">
                                New Jobs
                            </div>
                        </td>
                        <td style="padding: 20px; text-align: center;
                                   border-right: 1px solid #e2e8f0;">
                            <div style="font-size: 28px; font-weight: 700;
                                        color: #22c55e;">
                                {len([j for j in jobs if (j.get('ai_score') or 0) >= 7])}
                            </div>
                            <div style="font-size: 12px; color: #64748b;
                                        text-transform: uppercase; letter-spacing: 0.05em;">
                                High Match
                            </div>
                        </td>
                        <td style="padding: 20px; text-align: center;">
                            <div style="font-size: 28px; font-weight: 700;
                                        color: #3b82f6;">
                                {len(stats.get('sources', {}))}
                            </div>
                            <div style="font-size: 12px; color: #64748b;
                                        text-transform: uppercase; letter-spacing: 0.05em;">
                                Sources
                            </div>
                        </td>
                    </tr>
                </table>
            </td>
        </tr>
    </table>

    <!-- Source Breakdown -->
    <table width="100%" cellpadding="0" cellspacing="0"
           style="max-width: 640px; margin: 0 auto;">
        <tr>
            <td style="padding: 0 24px 16px;">
                <table width="100%" cellpadding="0" cellspacing="0"
                       style="background: white; border-radius: 8px;
                              box-shadow: 0 1px 3px rgba(0,0,0,0.05);">
                    <tr>
                        <td colspan="3" style="padding: 12px 8px 4px; font-size: 12px;
                                               color: #94a3b8; text-transform: uppercase;
                                               letter-spacing: 0.05em;">
                            Sources
                        </td>
                    </tr>
                    {source_rows}
                </table>
            </td>
        </tr>
    </table>

    <!-- Job Listings -->
    <table width="100%" cellpadding="0" cellspacing="0"
           style="max-width: 640px; margin: 0 auto;">
        <tr>
            <td style="padding: 0 24px 24px;">
                <table width="100%" cellpadding="0" cellspacing="0"
                       style="background: white; border-radius: 12px;
                              box-shadow: 0 1px 3px rgba(0,0,0,0.1);">
                    {job_rows if job_rows else '''
                    <tr>
                        <td style="padding: 40px 24px; text-align: center;
                                   color: #94a3b8; font-size: 14px;">
                            No new jobs found today. All sources returned previously seen listings.
                        </td>
                    </tr>
                    '''}
                </table>
            </td>
        </tr>
    </table>

    <!-- Footer -->
    <table width="100%" cellpadding="0" cellspacing="0"
           style="max-width: 640px; margin: 0 auto;">
        <tr>
            <td style="padding: 0 24px 32px; text-align: center;">
                <p style="color: #94a3b8; font-size: 12px; margin: 0;">
                    Scores powered by Claude AI. Scraped from {len(stats.get('sources', {}))}
                    sources. Database contains {stats.get('total_jobs', 0)} total listings.
                </p>
                <p style="color: #cbd5e1; font-size: 11px; margin: 8px 0 0;">
                    Automated Job Scraper v1.0
                </p>
            </td>
        </tr>
    </table>
</body>
</html>"""

    return html


def send_digest_email(html: str, job_count: int) -> Optional[str]:
    """Send the digest email via Resend REST API.

    Args:
        html: Complete HTML email body.
        job_count: Number of jobs included (for subject line).

    Returns:
        Resend message ID on success, None on failure.
    """
    today = datetime.now().strftime("%b %d")

    payload = {
        "from": EMAIL_FROM,
        "to": [EMAIL_TO],
        "subject": f"Job Digest: {job_count} new matches - {today}",
        "html": html,
    }

    try:
        resp = requests.post(
            "https://api.resend.com/emails",
            headers={
                "Authorization": f"Bearer {RESEND_API_KEY}",
                "Content-Type": "application/json",
            },
            json=payload,
            timeout=15,
        )

        if resp.status_code in (200, 201):
            data = resp.json()
            msg_id = data.get("id", "unknown")
            log.info(f"Email sent successfully. Resend ID: {msg_id}")
            return msg_id
        else:
            log.error(f"Resend API error {resp.status_code}: {resp.text}")
            return None

    except requests.RequestException as e:
        log.error(f"Email send failed: {e}")
        return None


def record_email_send(recipient: str, job_count: int, resend_id: str,
                      job_ids: List[int]):
    """Record the email send and mark jobs as emailed."""
    conn = sqlite3.connect(DB_PATH)
    cursor = conn.cursor()
    now = datetime.now().isoformat()

    # Record the send
    cursor.execute("""
        INSERT INTO email_sends (recipient, jobs_included, resend_id, status)
        VALUES (?, ?, ?, 'sent')
    """, (recipient, job_count, resend_id))

    # Mark jobs as emailed
    for job_id in job_ids:
        cursor.execute("""
            UPDATE jobs SET emailed = 1, emailed_at = ? WHERE id = ?
        """, (now, job_id))

    conn.commit()
    conn.close()


def run_pipeline():
    """Main pipeline: scrape -> deduplicate -> score -> email."""
    start_time = time.time()
    log.info("=" * 60)
    log.info("Starting job scraper pipeline")
    log.info("=" * 60)

    # Initialize database if needed
    conn = sqlite3.connect(DB_PATH)
    conn.executescript(SCHEMA)
    conn.commit()
    conn.close()

    # -----------------------------------------------------------------------
    # Stage 1: Scrape all sources
    # -----------------------------------------------------------------------
    scrapers = [
        RemoteOKScraper(),
        WWRScraper(),
        LinkedInScraper(),
        JobicyScraper(),
        HimalayasScraper(),
    ]

    source_stats = {}
    total_new = 0

    for scraper in scrapers:
        scrape_start = time.time()
        try:
            log.info(f"--- Scraping {scraper.name} ---")
            jobs = scraper.scrape()
            result = scraper.save_jobs(jobs)
            duration = time.time() - scrape_start

            source_stats[scraper.name] = result
            total_new += result["new"]

            # Record the scrape run
            conn = sqlite3.connect(DB_PATH)
            conn.execute("""
                INSERT INTO scrape_runs
                (source, jobs_found, jobs_new, jobs_duplicate, duration_secs)
                VALUES (?, ?, ?, ?, ?)
            """, (scraper.name, len(jobs), result["new"],
                  result["duplicate"], round(duration, 2)))
            conn.commit()
            conn.close()

            log.info(f"[{scraper.name}] Done: {result['new']} new, "
                     f"{result['duplicate']} duplicates ({duration:.1f}s)")

        except Exception as e:
            log.error(f"[{scraper.name}] Scraper crashed: {e}", exc_info=True)
            source_stats[scraper.name] = {"new": 0, "duplicate": 0}

            # Record the error
            conn = sqlite3.connect(DB_PATH)
            conn.execute("""
                INSERT INTO scrape_runs (source, error, duration_secs)
                VALUES (?, ?, ?)
            """, (scraper.name, str(e), round(time.time() - scrape_start, 2)))
            conn.commit()
            conn.close()

    log.info(f"Scraping complete: {total_new} new jobs across all sources")

    # -----------------------------------------------------------------------
    # Stage 2: AI Scoring
    # -----------------------------------------------------------------------
    if total_new == 0:
        log.info("No new jobs to score. Skipping AI scoring and email.")
        return

    # Fetch unscored jobs from the database
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    cursor = conn.cursor()
    cursor.execute("""
        SELECT id, source, title, company, location, url, description,
               tags, salary_min, salary_max, salary_currency
        FROM jobs
        WHERE ai_score IS NULL
        ORDER BY scraped_at DESC
        LIMIT 100
    """)
    unscored = [dict(row) for row in cursor.fetchall()]
    conn.close()

    log.info(f"Scoring {len(unscored)} unscored jobs")
    scored_jobs = score_jobs_with_ai(unscored)
    save_scores(scored_jobs)

    # -----------------------------------------------------------------------
    # Stage 3: Build and Send Email Digest
    # -----------------------------------------------------------------------
    # Fetch today's scored, un-emailed jobs
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    cursor = conn.cursor()
    cursor.execute("""
        SELECT id, source, title, company, location, url, description,
               tags, salary_min, salary_max, salary_currency,
               ai_score, ai_reasoning
        FROM jobs
        WHERE emailed = 0
          AND ai_score IS NOT NULL
          AND ai_score >= 3.0
        ORDER BY ai_score DESC
        LIMIT 30
    """)
    email_jobs = [dict(row) for row in cursor.fetchall()]

    # Total jobs in database (for footer)
    total_jobs = cursor.execute("SELECT COUNT(*) FROM jobs").fetchone()[0]
    conn.close()

    if not email_jobs:
        log.info("No jobs scored >= 3.0 to include in email")
        return

    # Build stats for email
    stats = {
        "new_jobs": total_new,
        "total_jobs": total_jobs,
        "sources": source_stats,
    }

    html = generate_email_html(email_jobs, stats)

    # Send the email
    resend_id = send_digest_email(html, len(email_jobs))
    if resend_id:
        job_ids = [j["id"] for j in email_jobs]
        record_email_send(EMAIL_TO, len(email_jobs), resend_id, job_ids)
        log.info(f"Digest sent with {len(email_jobs)} jobs")
    else:
        log.error("Failed to send digest email")

    elapsed = time.time() - start_time
    log.info(f"Pipeline complete in {elapsed:.1f}s")
    log.info("=" * 60)


if __name__ == "__main__":
    run_pipeline()
